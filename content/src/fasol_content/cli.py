import argparse
import os
import sys
from pathlib import Path

from fasol_content.build import BuildError, build_pack
from fasol_content.sign import new_key, sign_pack
from fasol_content.validate import validate_pack

FLAVORS = ["dev", "staging", "prod"]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="fasol-content")
    commands = parser.add_subparsers(dest="command", required=True)
    validate = commands.add_parser("validate", help="validate a content pack")
    validate.add_argument("pack_dir", type=Path)
    validate.add_argument("--flavor", choices=FLAVORS, default="dev")
    build = commands.add_parser("build", help="build the runtime pack the app reads")
    build.add_argument("pack_dir", type=Path)
    build.add_argument("--flavor", choices=FLAVORS, default="dev")
    build.add_argument("--dest", type=Path, required=True)
    build.add_argument("--audio-dir", type=Path, help="recorded clips, named <sha256>.opus")
    build.add_argument("--image-dir", type=Path, help="real gallery photos, named <sha256>.jpg")
    sign = commands.add_parser("sign", help="write and sign the manifest of a built pack")
    sign.add_argument("built_dir", type=Path)
    sign.add_argument("--key", type=Path, required=True, help="Ed25519 private key, PEM")
    keygen = commands.add_parser("keygen", help="make a pack-signing key pair")
    keygen.add_argument("--private-out", type=Path, required=True)
    args = parser.parse_args(argv)

    if args.command == "validate":
        errors = validate_pack(args.pack_dir, args.flavor)
        _report(errors)
        print(f"{args.pack_dir}: {'OK' if not errors else f'{len(errors)} error(s)'}")
        return 1 if errors else 0
    if args.command == "sign":
        manifest = sign_pack(args.built_dir, args.key.read_bytes())
        print(manifest["content_version"])
        return 0
    if args.command == "keygen":
        private_pem, public_b64 = new_key()
        # Owner-only, and never over an existing key.
        fd = os.open(args.private_out, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "wb") as out:
            out.write(private_pem)
        print(public_b64)
        return 0
    try:
        dest = build_pack(args.pack_dir, args.flavor, args.dest, args.audio_dir, args.image_dir)
    except BuildError as error:
        _report(error.errors)
        return 1
    print(dest)
    return 0


def _report(errors: list[str]) -> None:
    for error in errors:
        print(f"ERROR {error}", file=sys.stderr)
