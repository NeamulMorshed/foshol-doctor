import argparse
import sys
from pathlib import Path

from fasol_content.validate import validate_pack


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="fasol-content")
    commands = parser.add_subparsers(dest="command", required=True)
    validate = commands.add_parser("validate", help="validate a content pack")
    validate.add_argument("pack_dir", type=Path)
    validate.add_argument("--flavor", choices=["dev", "staging", "prod"], default="dev")
    args = parser.parse_args(argv)

    errors = validate_pack(args.pack_dir, args.flavor)
    for error in errors:
        print(f"ERROR {error}", file=sys.stderr)
    print(f"{args.pack_dir}: {'OK' if not errors else f'{len(errors)} error(s)'}")
    return 1 if errors else 0
