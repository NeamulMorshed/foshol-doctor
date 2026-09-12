"""`fasol-ml`: recover, convert, pack and check the Stage 1 rice model."""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

from fasol_ml import pack as packlib
from fasol_ml.recover import EntryStatus, recover

DEFAULT_VERSION = "rice-v0.1.0"
DEFAULT_WORK_DIR = Path(".work")
DEFAULT_VARIANT = "float16"
MODEL_INPUT_SHAPE = [1, 224, 224, 3]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="fasol-ml")
    commands = parser.add_subparsers(dest="command", required=True)

    recover_p = commands.add_parser(
        "recover", help="recover entries from the (possibly truncated) zip"
    )
    recover_p.add_argument("zip", type=Path)
    recover_p.add_argument("--dest", type=Path, required=True)

    convert_p = commands.add_parser("convert", help="convert ONNX to TFLite")
    convert_p.add_argument("onnx", type=Path)
    convert_p.add_argument("--variant", default=DEFAULT_VARIANT)
    convert_p.add_argument("--dest", type=Path, required=True)

    pack_p = commands.add_parser("pack", help="write the pack's JSON files and model.lock")
    pack_p.add_argument("--recovered", type=Path, required=True)
    pack_p.add_argument("--version", default=DEFAULT_VERSION)
    pack_p.add_argument("--model", type=Path, required=True)
    pack_p.add_argument("--dest", type=Path, required=True)
    pack_p.add_argument("--variant", default=DEFAULT_VARIANT)
    pack_p.add_argument(
        "--source-zip-sha256",
        default=None,
        help="the delivered zip's sha256; read from <recovered>/source.json when omitted",
    )

    install_p = commands.add_parser(
        "install", help="recover, convert, pack, and check against model.lock"
    )
    install_p.add_argument("zip", type=Path)
    install_p.add_argument("--dest", type=Path, required=True)
    install_p.add_argument("--version", default=DEFAULT_VERSION)
    install_p.add_argument("--variant", default=DEFAULT_VARIANT)
    install_p.add_argument("--work-dir", type=Path, default=DEFAULT_WORK_DIR)
    install_p.add_argument(
        "--write-lock",
        action="store_true",
        help="write model.lock from this build instead of verifying against it",
    )

    reference_p = commands.add_parser("reference", help="synthetic JPEGs and reference.json")
    reference_p.add_argument("--dest", type=Path, required=True)
    reference_p.add_argument("--onnx", type=Path, default=DEFAULT_WORK_DIR / "fasol_doctor.onnx")
    reference_p.add_argument("--classes", type=Path, default=DEFAULT_WORK_DIR / "classes.json")
    reference_p.add_argument("--count", type=int, default=3)
    reference_p.add_argument("--seed", type=int, default=0)

    parity_p = commands.add_parser(
        "parity", help="the §3 table: TFLite vs ONNX over a photo folder"
    )
    parity_p.add_argument("assets_dir", type=Path)
    parity_p.add_argument("--photos", type=Path, required=True)
    parity_p.add_argument("--onnx", type=Path, default=DEFAULT_WORK_DIR / "fasol_doctor.onnx")
    parity_p.add_argument("--labels", type=Path, default=None)

    args = parser.parse_args(argv)

    if args.command == "recover":
        return _recover_command(args)
    if args.command == "convert":
        return _convert_command(args)
    if args.command == "pack":
        return _pack_command(args)
    if args.command == "install":
        return _install_command(args)
    if args.command == "reference":
        return _reference_command(args)
    if args.command == "parity":
        return _parity_command(args)
    parser.error(f"unknown command {args.command!r}")
    return 2  # pragma: no cover -- parser.error already exits


def _recover_command(args: argparse.Namespace) -> int:
    entries = recover(args.zip, args.dest)
    for entry in entries:
        print(f"{entry.name}: {entry.status.value} ({entry.detail})")
    return 0


def _convert_command(args: argparse.Namespace) -> int:
    from fasol_ml.convert import convert

    path = convert(args.onnx, args.dest, variant=args.variant)
    print(path)
    return 0


def _pack_command(args: argparse.Namespace) -> int:
    from fasol_ml.convert import onnx2tf_version, tensorflow_version

    classes = json.loads((args.recovered / "classes.json").read_text(encoding="utf-8"))
    packlib.write_pack(classes, args.version, args.dest)  # also creates args.dest

    model_path = args.dest / "model.tflite"
    shutil.copy2(args.model, model_path)

    onnx_path = args.recovered / "fasol_doctor.onnx"
    onnx_sha256 = packlib.sha256_file(onnx_path) if onnx_path.exists() else ""

    source_zip_sha256 = args.source_zip_sha256
    if source_zip_sha256 is None:
        manifest_path = args.recovered / "source.json"
        if manifest_path.exists():
            source_zip_sha256 = json.loads(manifest_path.read_text(encoding="utf-8"))[
                "source_zip_sha256"
            ]
        else:
            print(
                "error: --source-zip-sha256 not given, and no source.json manifest "
                f"in {args.recovered} (run `fasol-ml recover` first, or pass the hash explicitly)",
                file=sys.stderr,
            )
            return 1

    lock = packlib.build_lock(
        model_path,
        variant=args.variant,
        input=MODEL_INPUT_SHAPE,
        output=[1, len(classes)],
        source_zip_sha256=source_zip_sha256,
        onnx_sha256=onnx_sha256,
        converter={"onnx2tf": onnx2tf_version(), "tensorflow": tensorflow_version()},
    )
    packlib.write_lock(lock, args.dest)
    print(f"model.lock: sha256={lock.sha256} size={lock.size}")
    return 0


def _install_command(args: argparse.Namespace) -> int:
    from fasol_ml.convert import convert, onnx2tf_version, tensorflow_version

    entries = recover(args.zip, args.work_dir)  # also creates args.work_dir
    for entry in entries:
        print(f"{entry.name}: {entry.status.value} ({entry.detail})")

    by_name = {e.name: e for e in entries}
    for required in ("fasol_doctor.onnx", "classes.json"):
        if by_name.get(required) is None or by_name[required].status is not EntryStatus.OK:
            print(f"error: {required} did not recover from {args.zip}", file=sys.stderr)
            return 1

    classes = json.loads((args.work_dir / "classes.json").read_text(encoding="utf-8"))
    onnx_path = args.work_dir / "fasol_doctor.onnx"
    # Recorded before convert(): onnx2tf can rewrite its input file in place (a
    # shape-estimation cleanup step), so the delivered model's own hash has to be
    # taken from the pristine, just-recovered bytes, not after conversion has run.
    onnx_sha256 = packlib.sha256_file(onnx_path)
    tflite_path = args.work_dir / f"model_{args.variant}.tflite"
    convert(onnx_path, tflite_path, variant=args.variant)

    # Built and (in verify mode) checked entirely in the work directory: --dest is
    # never touched until we know the build is one we actually want to ship. A
    # rebuild that doesn't match the committed model.lock must never land a bad
    # model.tflite (or a mismatched labels.json/calibration.json/eval_report.json)
    # where the next `flutter build` would bundle it.
    manifest = json.loads((args.work_dir / "source.json").read_text(encoding="utf-8"))
    lock = packlib.build_lock(
        tflite_path,
        variant=args.variant,
        input=MODEL_INPUT_SHAPE,
        output=[1, len(classes)],
        source_zip_sha256=manifest["source_zip_sha256"],
        onnx_sha256=onnx_sha256,
        converter={"onnx2tf": onnx2tf_version(), "tensorflow": tensorflow_version()},
        file_name="model.tflite",
    )

    lock_path = args.dest / "model.lock"
    if not args.write_lock:
        if not lock_path.exists():
            print(
                f"error: {lock_path} doesn't exist yet -- run with --write-lock first",
                file=sys.stderr,
            )
            return 1
        existing = packlib.load_lock(lock_path)
        try:
            packlib.verify_lock(tflite_path, existing)
        except packlib.LockMismatch as error:
            print(f"error: {error}", file=sys.stderr)
            return 1

    # Verification (or --write-lock) passed: now it's safe to stage the pack.
    args.dest.mkdir(parents=True, exist_ok=True)
    shutil.copy2(tflite_path, args.dest / "model.tflite")
    packlib.write_pack(classes, args.version, args.dest)

    if args.write_lock:
        packlib.write_lock(lock, args.dest)
        print(f"model.lock written: sha256={lock.sha256} size={lock.size}")
    else:
        print(f"model.lock verified: sha256={lock.sha256} size={lock.size}")
    return 0


def _reference_command(args: argparse.Namespace) -> int:
    from fasol_ml.reference import generate_fixtures

    labels = json.loads(args.classes.read_text(encoding="utf-8"))
    report = generate_fixtures(args.onnx, labels, args.dest, count=args.count, seed=args.seed)
    for name, row in report.items():
        print(f"{name}: {row['top']}")
    return 0


def _parity_command(args: argparse.Namespace) -> int:
    from fasol_ml.parity import parity_report

    labels_path = args.labels or (args.assets_dir / "labels.json")
    labels = json.loads(labels_path.read_text(encoding="utf-8"))
    report = parity_report(args.assets_dir, args.photos, onnx_path=args.onnx, labels=labels)
    for name, row in report["rows"].items():
        print(f"{name}: onnx={row['onnx_top']} tflite={row['tflite_top']} max_dp={row['max_dp']}")
    print(f"agree={report['agree']} max_dp={report['max_dp']}")
    return 0
