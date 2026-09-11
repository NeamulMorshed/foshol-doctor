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
    policy, policy_error = _load_optional(
        pack_dir / "rules" / "evidence_policy.yaml", "rules/evidence_policy.yaml"
    )
    locations, locations_error = _load_optional(pack_dir / "locations.yaml", "locations.yaml")

    errors = _schema_errors("pack", pack, "pack.yaml")
    for name, doc in problems.items():
        errors += _schema_errors("problem", doc, f"problems/{name}.yaml")
    for name, doc in treatments.items():
        errors += _schema_errors("treatment", doc, f"treatments/{name}.yaml")
    errors += [error for error in (policy_error, locations_error) if error]
    if policy is not None:
        errors += _schema_errors("evidence-policy", policy, "rules/evidence_policy.yaml")
    if locations is not None:
        errors += _schema_errors("locations", locations, "locations.yaml")
    if errors:
        return errors

    errors += _check_problems(pack, problems, treatments)
    errors += _check_treatments(pack, treatments, flavor)
    keys = _referenced_keys(problems, treatments, locations)
    errors += _check_strings_and_audio(pack_dir, pack, keys, flavor)
    return errors


def _load(path: Path) -> Any:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def _load_optional(path: Path, where: str) -> tuple[Any, str | None]:
    try:
        text = path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return None, f"{where}: missing file"
    return yaml.safe_load(text), None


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
        if flavor == "prod" and "fixture" in treatment["reviewed_by"].lower():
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
    audio_lock, error = _load_optional(pack_dir / "audio.lock", "audio.lock")
    if error:
        errors.append(error)
        audio_lock = {}
    elif not isinstance(audio_lock, dict):
        errors.append("audio.lock: must be a mapping of language to audio entries")
        audio_lock = {}

    for lang in pack["languages"]:
        where = f"strings/{lang}.yaml"
        strings, error = _load_optional(pack_dir / "strings" / f"{lang}.yaml", where)
        if error:
            errors.append(error)
            strings = {}
        elif not isinstance(strings, dict):
            errors.append(f"{where}: must be a mapping of key to text")
            strings = {}

        audio = audio_lock.get(lang)
        if audio is not None and not isinstance(audio, dict):
            errors.append(f"audio.lock: {lang} must be a mapping of key to audio entry")
            audio = None
        audio = audio or {}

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


def _referenced_keys(problems: dict, treatments: dict, locations: dict) -> set[str]:
    keys: set[str] = set()
    for problem in problems.values():
        keys.add(problem["name_key"])
        keys.update(problem["typical_signs_keys"])
        keys.update(look_alike["why_key"] for look_alike in problem["look_alikes"])
    for treatment in treatments.values():
        keys.update(step["key"] for step in treatment["steps"])
        keys.update(treatment["do_not_keys"])
        keys.update(treatment.get("safety_keys", []))
        if "act_within_key" in treatment:
            keys.add(treatment["act_within_key"])
    for district in locations["districts"]:
        keys.add(district["name_key"])
        for upazila in district["upazilas"]:
            keys.add(upazila["name_key"])
            keys.update(union["name_key"] for union in upazila["unions"])
    return keys
