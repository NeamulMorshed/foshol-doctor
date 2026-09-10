import json
from pathlib import Path
from typing import Any

import yaml
from jsonschema import Draft202012Validator

SCHEMA_DIR = Path(__file__).resolve().parents[3] / "contracts" / "content-pack" / "v1"
NO_PROBLEM_FILE_NEEDED = {"healthy", "not_rice_leaf"}


def validate_pack(pack_dir: Path, flavor: str) -> list[str]:
    pack = _load(pack_dir / "pack.yaml")
    problems = {p.stem: _load(p) for p in sorted((pack_dir / "problems").glob("*.yaml"))}
    treatments = {t.stem: _load(t) for t in sorted((pack_dir / "treatments").glob("*.yaml"))}

    errors = _schema_errors("pack", pack, "pack.yaml")
    for name, doc in problems.items():
        errors += _schema_errors("problem", doc, f"problems/{name}.yaml")
    for name, doc in treatments.items():
        errors += _schema_errors("treatment", doc, f"treatments/{name}.yaml")
    if errors:
        return errors

    errors += _check_problems(pack, problems, treatments)
    errors += _check_treatments(pack, treatments, flavor)
    keys = _referenced_keys(problems, treatments)
    errors += _check_strings_and_audio(pack_dir, pack, keys, flavor)
    return errors


def _load(path: Path) -> Any:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def _schema_errors(kind: str, doc: Any, where: str) -> list[str]:
    schema = json.loads((SCHEMA_DIR / f"{kind}.schema.json").read_text(encoding="utf-8"))
    errors = []
    for error in sorted(Draft202012Validator(schema).iter_errors(doc), key=lambda e: e.json_path):
        # Name the failing field, so "[] should be non-empty" says which list.
        field = ".".join(str(part) for part in error.absolute_path)
        errors.append(
            f"{where}: {field}: {error.message}" if field else f"{where}: {error.message}"
        )
    return errors


def _check_problems(pack: dict, problems: dict, treatments: dict) -> list[str]:
    errors = [
        f"problem_ids: {pid} has no problems/{pid}.yaml"
        for pid in pack["problem_ids"]
        if pid not in NO_PROBLEM_FILE_NEEDED and pid not in problems
    ]
    for name, problem in problems.items():
        treatment_id = problem.get("treatment_id")
        if treatment_id and treatment_id not in treatments:
            errors.append(
                f"problems/{name}.yaml: treatment_id {treatment_id} has no treatment file"
            )
    return errors


def _check_treatments(pack: dict, treatments: dict, flavor: str) -> list[str]:
    errors = []
    for name, treatment in treatments.items():
        where = f"treatments/{name}.yaml"
        if treatment["problem_id"] not in pack["problem_ids"]:
            errors.append(f"{where}: problem_id {treatment['problem_id']} is not in pack.yaml")
        if flavor == "prod" and treatment["reviewed_by"].startswith("fixture"):
            errors.append(
                f"{where}: reviewed_by {treatment['reviewed_by']!r} is not an agronomist sign-off"
            )
        seen_purchase = False
        for number, step in enumerate(treatment["steps"], start=1):
            if step.get("shareable") and step["kind"] != "free":
                errors.append(f"{where}: step {number} is shareable but kind is {step['kind']}")
            if step["kind"] == "purchase":
                seen_purchase = True
            elif seen_purchase:
                errors.append(
                    f"{where}: free step {number} comes after a purchase step (free actions first)"
                )
    return errors


def _check_strings_and_audio(pack_dir: Path, pack: dict, keys: set[str], flavor: str) -> list[str]:
    errors = []
    audio_lock = _load(pack_dir / "audio.lock") or {}
    for lang in pack["languages"]:
        strings = _load(pack_dir / "strings" / f"{lang}.yaml") or {}
        audio = audio_lock.get(lang) or {}
        for key in sorted(keys | set(strings)):
            if key not in strings:
                errors.append(f"strings/{lang}.yaml: missing text for {key}")
            entry = audio.get(key)
            if entry is None:
                errors.append(f"audio.lock: missing {lang} audio for {key}")
            elif flavor == "prod" and entry.get("source") == "tts-placeholder":
                errors.append(
                    f"audio.lock: {lang}/{key} is a tts-placeholder (not allowed in prod)"
                )
    return errors


def _referenced_keys(problems: dict, treatments: dict) -> set[str]:
    keys: set[str] = set()
    for problem in problems.values():
        keys.add(problem["name_key"])
        keys.update(problem["typical_signs_keys"])
        keys.update(look_alike["why_key"] for look_alike in problem["look_alikes"])
    for treatment in treatments.values():
        keys.update(step["key"] for step in treatment["steps"])
        keys.update(treatment["do_not_keys"])
        keys.update(treatment.get("safety_keys", []))
    return keys
