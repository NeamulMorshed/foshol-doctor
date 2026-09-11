import argparse
import sys
from pathlib import Path

from fasol_content.build import BuildError, build_pack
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
    args = parser.parse_args(argv)

    if args.command == "validate":
        errors = validate_pack(args.pack_dir, args.flavor)
        _report(errors)
        print(f"{args.pack_dir}: {'OK' if not errors else f'{len(errors)} error(s)'}")
        return 1 if errors else 0
    try:
        dest = build_pack(args.pack_dir, args.flavor, args.dest, args.audio_dir)
    except BuildError as error:
        _report(error.errors)
        return 1
    print(dest)
    return 0


def _report(errors: list[str]) -> None:
    for error in errors:
        print(f"ERROR {error}", file=sys.stderr)
